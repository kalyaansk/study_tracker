import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../app/theme/glass_tokens.dart';

/// Curated group color palette harmonized with the Luminous Liquid Glass canvas.
const List<String> kGroupColorPalette = [
  '#38BDF8', // College — Sky Blue
  '#34D399', // Placements — Mint Emerald
  '#FBBF24', // GATE — Warm Gold
  '#C084FC', // Projects — Soft Lavender (Stitch)
  '#6CCBD4', // Aqua Cyan
  '#FB7185', // Coral Rose
  '#F472B6', // Soft Pink
  '#818CF8', // Periwinkle Indigo
];

/// Curated subject & group Material Symbols icons matching Stitch screens.
const Map<String, IconData> kSubjectIcons = {
  'code': Symbols.code,
  'functions': Symbols.functions,
  'terminal': Symbols.terminal,
  'psychology': Symbols.psychology,
  'memory': Symbols.memory,
  'smart_toy': Symbols.smart_toy,
  'menu_book': Symbols.menu_book,
  'science': Symbols.science,
  'calculate': Symbols.calculate,
  'architecture': Symbols.architecture,
  'database': Symbols.database,
  'bolt': Symbols.bolt,
  'school': Symbols.school,
  'work': Symbols.work,
  'rocket_launch': Symbols.rocket_launch,
  'folder': Symbols.folder,
};

IconData resolveSubjectIcon(String key) {
  return kSubjectIcons[key] ?? Symbols.menu_book;
}

Color parseHexColor(String hex, {Color fallback = GlassTokens.groupCollege}) {
  final cleaned = hex.trim().replaceFirst('#', '');
  if (cleaned.length == 6) {
    final value = int.tryParse('FF$cleaned', radix: 16);
    if (value != null) return Color(value);
  } else if (cleaned.length == 8) {
    final value = int.tryParse(cleaned, radix: 16);
    if (value != null) return Color(value);
  }
  return fallback;
}

/// Derives a cohesive shade within a parent Group's color family for a Subject.
Color deriveSubjectShade(Color groupColor, int shadeIndex) {
  if (shadeIndex <= 0) return groupColor;
  final hsl = HSLColor.fromColor(groupColor);
  const offsets = [0.0, 0.11, -0.09, 0.18, -0.15, 0.06];
  final delta = offsets[shadeIndex % offsets.length];
  final hueShift = (shadeIndex % 3 == 1) ? 8.0 : (shadeIndex % 3 == 2 ? -8.0 : 0.0);
  return hsl
      .withHue((hsl.hue + hueShift) % 360)
      .withLightness((hsl.lightness + delta).clamp(0.42, 0.80))
      .toColor();
}
