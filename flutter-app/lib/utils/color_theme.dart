import 'package:flutter/material.dart';

/// One of 8 accent-color presets, each a 10-shade (50..900) ramp — mirrors
/// `COLOR_THEMES` in the original app, applied there as CSS custom
/// properties; here as a Flutter `ColorScheme.seed`.
class ColorThemePreset {
  final String id;
  final String label;
  final Color seed;
  const ColorThemePreset(this.id, this.label, this.seed);
}

const List<ColorThemePreset> colorThemePresets = [
  ColorThemePreset('blue', 'Blue', Color(0xFF3B82F6)),
  ColorThemePreset('green', 'Green', Color(0xFF22C55E)),
  ColorThemePreset('purple', 'Purple', Color(0xFF8B5CF6)),
  ColorThemePreset('rose', 'Rose', Color(0xFFF43F5E)),
  ColorThemePreset('orange', 'Orange', Color(0xFFF97316)),
  ColorThemePreset('teal', 'Teal', Color(0xFF14B8A6)),
  ColorThemePreset('indigo', 'Indigo', Color(0xFF6366F1)),
  ColorThemePreset('amber', 'Amber', Color(0xFFF59E0B)),
];

ColorThemePreset colorThemeById(String id) =>
    colorThemePresets.firstWhere((p) => p.id == id, orElse: () => colorThemePresets.first);
