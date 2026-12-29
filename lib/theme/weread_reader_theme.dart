import 'dart:io';

import 'package:flutter/material.dart';
import 'package:wild/theme/app_fonts.dart';
import 'package:wild/widgets/apple_glass_chrome.dart' show usesAppleGlass;

/// Whether the active platform should render the WeRead-style iOS reader UI.
bool useWeReadIosReader(BuildContext context) => usesAppleGlass;

/// Resolves the requested reader font family when WeRead presets are active.
/// Returns [chapterFont] first, then honors explicit `system` or `default`
/// presets (overriding any custom imported font), and falls back to
/// [fallbackFamily] for `custom` or non-WeRead platforms (`preset == null`).
String resolveWeReadReaderFontFamily({
  required String? preset,
  required String fallbackFamily,
  String? chapterFont,
  bool? isApplePlatform,
}) {
  if (chapterFont != null) return chapterFont;
  if (preset == 'system') {
    final apple = isApplePlatform ?? (Platform.isIOS || Platform.isMacOS);
    return apple ? 'PingFang SC' : 'sans-serif';
  }
  if (preset == 'default') return appFontFamily;
  return fallbackFamily;
}

/// Curated WeRead (微信读书) paper and chrome palette preset.
class WeReadPaperTheme {
  const WeReadPaperTheme({
    required this.id,
    required this.label,
    required this.paper,
    required this.ink,
    required this.secondaryInk,
    required this.chromeBg,
    required this.surface,
    required this.divider,
    required this.accent,
    required this.dark,
  });

  final String id;
  final String label;
  final Color paper;
  final Color ink;
  final Color secondaryInk;
  final Color chromeBg;
  final Color surface;
  final Color divider;
  final Color accent;
  final bool dark;

  bool matches(Color bg, Color fg) =>
      paper.toARGB32() == bg.toARGB32() && ink.toARGB32() == fg.toARGB32();
}

const Color weReadLightAccent = Color(0xFF1B88EE);
const Color weReadDarkAccent = Color(0xFF3A9BFF);

const List<WeReadPaperTheme> wereadPaperThemes = <WeReadPaperTheme>[
  WeReadPaperTheme(
    id: 'white',
    label: '纯白',
    paper: Color(0xFFFFFFFF),
    ink: Color(0xFF262626),
    secondaryInk: Color(0xFF8A8F99),
    chromeBg: Color(0xFFFFFFFF),
    surface: Color(0xFFF5F6F7),
    divider: Color(0xFFEBECEF),
    accent: weReadLightAccent,
    dark: false,
  ),
  WeReadPaperTheme(
    id: 'gray',
    label: '浅灰',
    paper: Color(0xFFF5F5F5),
    ink: Color(0xFF262626),
    secondaryInk: Color(0xFF888C94),
    chromeBg: Color(0xFFFAFAFA),
    surface: Color(0xFFEFEFF1),
    divider: Color(0xFFE6E6E8),
    accent: weReadLightAccent,
    dark: false,
  ),
  WeReadPaperTheme(
    id: 'warm',
    label: '暖黄',
    paper: Color(0xFFF4ECD8),
    ink: Color(0xFF3A3024),
    secondaryInk: Color(0xFF8B7D6B),
    chromeBg: Color(0xFFFAF4E6),
    surface: Color(0xFFEFE6D1),
    divider: Color(0xFFE5DAC2),
    accent: weReadLightAccent,
    dark: false,
  ),
  WeReadPaperTheme(
    id: 'green',
    label: '护眼绿',
    paper: Color(0xFFD8E7D2),
    ink: Color(0xFF233325),
    secondaryInk: Color(0xFF657D68),
    chromeBg: Color(0xFFE6F0E2),
    surface: Color(0xFFD3E3CD),
    divider: Color(0xFFC4D7BD),
    accent: weReadLightAccent,
    dark: false,
  ),
  WeReadPaperTheme(
    id: 'deepBlue',
    label: '墨蓝',
    paper: Color(0xFF16202E),
    ink: Color(0xFFB6C4D8),
    secondaryInk: Color(0xFF6C7E96),
    chromeBg: Color(0xFF1B2738),
    surface: Color(0xFF233247),
    divider: Color(0xFF2A3A52),
    accent: weReadDarkAccent,
    dark: true,
  ),
  WeReadPaperTheme(
    id: 'dark',
    label: '夜间',
    paper: Color(0xFF1C1C1E),
    ink: Color(0xFFB5B5BA),
    secondaryInk: Color(0xFF6E6E73),
    chromeBg: Color(0xFF242426),
    surface: Color(0xFF2E2E32),
    divider: Color(0xFF35353A),
    accent: weReadDarkAccent,
    dark: true,
  ),
  WeReadPaperTheme(
    id: 'oled',
    label: '纯黑',
    paper: Color(0xFF000000),
    ink: Color(0xFFA5A5AA),
    secondaryInk: Color(0xFF5C5C61),
    chromeBg: Color(0xFF141416),
    surface: Color(0xFF1E1E22),
    divider: Color(0xFF27272C),
    accent: weReadDarkAccent,
    dark: true,
  ),
];

WeReadPaperTheme? findWeReadPaperThemeById(String id) {
  for (final theme in wereadPaperThemes) {
    if (theme.id == id) return theme;
  }
  return null;
}

WeReadPaperTheme resolveWeReadPaperPreset({
  required String id,
  required bool dark,
}) {
  final found = findWeReadPaperThemeById(id);
  if (found != null && found.dark == dark) return found;
  return dark
      ? findWeReadPaperThemeById('dark')!
      : findWeReadPaperThemeById('white')!;
}

/// Harmonized chrome colors derived from the active reading paper & ink.
@immutable
class WeReadChromePalette {
  const WeReadChromePalette({
    required this.paper,
    required this.ink,
    required this.secondaryInk,
    required this.chromeBg,
    required this.surface,
    required this.divider,
    required this.accent,
    required this.isDark,
    this.matchedThemeId,
  });

  final Color paper;
  final Color ink;
  final Color secondaryInk;
  final Color chromeBg;
  final Color surface;
  final Color divider;
  final Color accent;
  final bool isDark;
  final String? matchedThemeId;

  static const Color selectionPopoverBg = Color(0xFF222428);
  static const Color selectionPopoverFg = Color(0xFFFFFFFF);
  static final Color selectionDivider = Colors.white.withValues(alpha: 0.14);

  Color get subtleText => ink.withValues(alpha: isDark ? 0.56 : 0.48);
  Color get chipBg => isDark
      ? Colors.white.withValues(alpha: 0.08)
      : Colors.black.withValues(alpha: 0.045);
  Color get activeChipBg => accent.withValues(alpha: isDark ? 0.22 : 0.12);
  Color get barrierColor => Colors.black.withValues(alpha: isDark ? 0.58 : 0.36);

  /// Ice-blue active card fill matching real WeRead iOS selection states.
  Color get selectedCardBg {
    if (isDark) return accent.withValues(alpha: 0.16);
    if (matchedThemeId == 'white' || matchedThemeId == 'gray') {
      return const Color(0xFFF1F8FF);
    }
    return Color.alphaBlend(accent.withValues(alpha: 0.08), chromeBg);
  }

  /// Stadium pill track fill for sliders and secondary buttons.
  Color get pillTrackBg =>
      (!isDark && matchedThemeId == 'white') ? const Color(0xFFF2F3F5) : surface;

  /// Elevated floating slider thumb fill.
  Color get thumbColor =>
      isDark ? const Color(0xFFF2F2F7) : const Color(0xFFFFFFFF);

  Color get cardShadowColor =>
      Colors.black.withValues(alpha: isDark ? 0.28 : 0.055);

  Color get dockShadowColor =>
      Colors.black.withValues(alpha: isDark ? 0.36 : 0.075);

  static WeReadChromePalette resolve({
    required Color paperColor,
    required Color textColor,
    required bool isDark,
  }) {
    for (final preset in wereadPaperThemes) {
      if (preset.dark == isDark && preset.matches(paperColor, textColor)) {
        return WeReadChromePalette(
          paper: preset.paper,
          ink: preset.ink,
          secondaryInk: preset.secondaryInk,
          chromeBg: preset.chromeBg,
          surface: preset.surface,
          divider: preset.divider,
          accent: preset.accent,
          isDark: preset.dark,
          matchedThemeId: preset.id,
        );
      }
    }
    final opaquePaper = paperColor.withValues(alpha: 1);
    final opaqueInk =
        textColor.a < 1 ? Color.alphaBlend(textColor, opaquePaper) : textColor;
    final chromeBg =
        isDark
            ? Color.lerp(opaquePaper, Colors.white, 0.055)!
            : Color.lerp(opaquePaper, Colors.white, 0.45)!;
    final surface =
        isDark
            ? Color.lerp(chromeBg, Colors.white, 0.07)!
            : Color.lerp(opaquePaper, Colors.black, 0.055)!;
    final divider =
        isDark
            ? Color.lerp(chromeBg, Colors.white, 0.12)!
            : Color.lerp(opaquePaper, Colors.black, 0.095)!;
    final secondaryInk = Color.lerp(opaqueInk, opaquePaper, 0.42)!;
    return WeReadChromePalette(
      paper: opaquePaper,
      ink: opaqueInk,
      secondaryInk: secondaryInk,
      chromeBg: chromeBg,
      surface: surface,
      divider: divider,
      accent: isDark ? weReadDarkAccent : weReadLightAccent,
      isDark: isDark,
    );
  }
}

/// Visual spacing density presets matching WeRead's three standard layouts.
class WeReadSpacingPreset {
  const WeReadSpacingPreset({
    required this.id,
    required this.label,
    required this.lineHeight,
    required this.paragraphSpacing,
    required this.horizontalPadding,
  });

  final String id;
  final String label;
  final double lineHeight;
  final double paragraphSpacing;
  final double horizontalPadding;

  bool matches({
    required double lineHeight,
    required double paragraphSpacing,
    required double leftPadding,
    required double rightPadding,
  }) =>
      (this.lineHeight - lineHeight).abs() < 0.06 &&
      (this.paragraphSpacing - paragraphSpacing).abs() < 1.0 &&
      (horizontalPadding - leftPadding).abs() < 1.0 &&
      (horizontalPadding - rightPadding).abs() < 1.0;
}

const List<WeReadSpacingPreset> wereadSpacingPresets = <WeReadSpacingPreset>[
  WeReadSpacingPreset(
    id: 'compact',
    label: '紧凑',
    lineHeight: 1.4,
    paragraphSpacing: 8,
    horizontalPadding: 16,
  ),
  WeReadSpacingPreset(
    id: 'standard',
    label: '适中',
    lineHeight: 1.65,
    paragraphSpacing: 14,
    horizontalPadding: 22,
  ),
  WeReadSpacingPreset(
    id: 'relaxed',
    label: '宽松',
    lineHeight: 1.95,
    paragraphSpacing: 22,
    horizontalPadding: 28,
  ),
];

/// Default WeRead standard typography for "恢复默认排版".
const double weReadDefaultFontSize = 18;
const int weReadDefaultFontWeight = 400;
const double weReadDefaultLineHeight = 1.65;
const double weReadDefaultParagraphSpacing = 14;
const double weReadDefaultHorizontalPadding = 22;
const double weReadDefaultTopPadding = 16;
const double weReadDefaultBottomPadding = 16;
