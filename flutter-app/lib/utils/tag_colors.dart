import 'package:flutter/material.dart';

/// 10-color palette tags cycle through via `colorIndex % 10` — mirrors the
/// original app's `TAG_COLORS` table (dot + badge colors per index).
const List<Color> tagColors = [
  Color(0xFFEF4444), // red
  Color(0xFFF97316), // orange
  Color(0xFFF59E0B), // amber
  Color(0xFFEAB308), // yellow
  Color(0xFF84CC16), // lime
  Color(0xFF22C55E), // green
  Color(0xFF14B8A6), // teal
  Color(0xFF06B6D4), // cyan
  Color(0xFF3B82F6), // blue
  Color(0xFF8B5CF6), // violet
];

Color colorForTagIndex(int index) => tagColors[index % tagColors.length];
