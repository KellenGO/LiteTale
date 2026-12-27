import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A curated reading paper & ink color pair with guaranteed readability.
class ReaderPaperPreset {
  const ReaderPaperPreset({
    required this.id,
    required this.label,
    required this.background,
    required this.text,
    required this.dark,
  });

  final String id;
  final String label;
  final Color background;
  final Color text;
  final bool dark;

  bool matches(Color bg, Color fg) =>
      background.toARGB32() == bg.toARGB32() && text.toARGB32() == fg.toARGB32();
}

const lightPaperPresets = <ReaderPaperPreset>[
  ReaderPaperPreset(
    id: 'pure_white',
    label: '纯白',
    background: Colors.white,
    text: Colors.black87,
    dark: false,
  ),
  ReaderPaperPreset(
    id: 'warm_paper',
    label: '素纸',
    background: Color(0xFFF7F3E8),
    text: Color(0xFF2E2923),
    dark: false,
  ),
  ReaderPaperPreset(
    id: 'parchment',
    label: '羊皮',
    background: Color(0xFFEFE5D1),
    text: Color(0xFF3A2F24),
    dark: false,
  ),
  ReaderPaperPreset(
    id: 'sage',
    label: '竹青',
    background: Color(0xFFE6EFE6),
    text: Color(0xFF223225),
    dark: false,
  ),
  ReaderPaperPreset(
    id: 'mist',
    label: '霜灰',
    background: Color(0xFFECEFF2),
    text: Color(0xFF242930),
    dark: false,
  ),
];

const darkPaperPresets = <ReaderPaperPreset>[
  ReaderPaperPreset(
    id: 'charcoal',
    label: '炭黑',
    background: Color(0xFF1A1A1A),
    text: Color(0xFFE0E0E0),
    dark: true,
  ),
  ReaderPaperPreset(
    id: 'oled_black',
    label: '纯黑',
    background: Color(0xFF000000),
    text: Color(0xFFCCCCCC),
    dark: true,
  ),
  ReaderPaperPreset(
    id: 'night_ink',
    label: '墨蓝',
    background: Color(0xFF131A24),
    text: Color(0xFFD6E0EC),
    dark: true,
  ),
  ReaderPaperPreset(
    id: 'warm_night',
    label: '暖夜',
    background: Color(0xFF1E1A16),
    text: Color(0xFFDFD5C5),
    dark: true,
  ),
  ReaderPaperPreset(
    id: 'forest_night',
    label: '松烟',
    background: Color(0xFF161E19),
    text: Color(0xFFD2DFD5),
    dark: true,
  ),
];

/// Returns the WCAG 2.x contrast ratio between [a] and [b] (1.0 to 21.0).
/// Translucent colors are composited over [a] before measuring luminance if
/// needed; callers typically pass opaque paper and text colors (though
/// `Colors.black87` has alpha ~0.87, so blend foreground over background).
double wcagContrastRatio(Color a, Color b) {
  final effectiveA = a.a < 1 ? Color.alphaBlend(a, b) : a;
  final effectiveB = b.a < 1 ? Color.alphaBlend(b, effectiveA) : b;
  final la = effectiveA.computeLuminance();
  final lb = effectiveB.computeLuminance();
  final l1 = math.max(la, lb);
  final l2 = math.min(la, lb);
  return (l1 + 0.05) / (l2 + 0.05);
}

/// Quick typography preset for the reader layout settings page.
class ReaderTypographyPreset {
  const ReaderTypographyPreset({
    required this.id,
    required this.label,
    required this.fontSize,
    required this.lineHeight,
    required this.paragraphSpacing,
  });

  final String id;
  final String label;
  final double fontSize;
  final double lineHeight;
  final double paragraphSpacing;

  bool matches({
    required double fontSize,
    required double lineHeight,
    required double paragraphSpacing,
  }) =>
      (this.fontSize - fontSize).abs() < 0.05 &&
      (this.lineHeight - lineHeight).abs() < 0.05 &&
      (this.paragraphSpacing - paragraphSpacing).abs() < 0.05;
}

const readerTypographyPresets = <ReaderTypographyPreset>[
  ReaderTypographyPreset(
    id: 'compact',
    label: '紧凑',
    fontSize: 16,
    lineHeight: 1.4,
    paragraphSpacing: 8,
  ),
  ReaderTypographyPreset(
    id: 'standard',
    label: '标准',
    fontSize: 18,
    lineHeight: 1.6,
    paragraphSpacing: 12,
  ),
  ReaderTypographyPreset(
    id: 'relaxed',
    label: '宽松',
    fontSize: 19,
    lineHeight: 1.9,
    paragraphSpacing: 20,
  ),
  ReaderTypographyPreset(
    id: 'large',
    label: '大字',
    fontSize: 23,
    lineHeight: 1.8,
    paragraphSpacing: 18,
  ),
];
