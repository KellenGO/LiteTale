import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wild/cubits/reader_background_cubit.dart';
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/services/ios_device_reader_bridge.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/weread/weread_primitives.dart';

/// WeRead Theme & Brightness panel modeled directly after Screenshot 12:
/// - Row 1: Thick stadium brightness slider with sun icon + `系统` pill
/// - Row 2 (`颜色`): 4 clean full-width color cards (white / warm / green /
///   black with blue crescent moon), scrollable to reveal gray / deepBlue / dark
/// - Row 3 (`背景`): Visual stadium oval swatches (pure / soft paper texture /
///   warm parchment texture / custom image or gradient preview)
class WeReadThemePanel extends StatefulWidget {
  const WeReadThemePanel({
    super.key,
    required this.palette,
    required this.settings,
    required this.onSelectTheme,
    required this.onUpdateSettings,
  });

  final WeReadChromePalette palette;
  final WeReadReaderSettings settings;
  final ValueChanged<WeReadPaperTheme> onSelectTheme;
  final ValueChanged<
    WeReadReaderSettings Function(WeReadReaderSettings current)
  >
  onUpdateSettings;

  @override
  State<WeReadThemePanel> createState() => _WeReadThemePanelState();
}

class _WeReadThemePanelState extends State<WeReadThemePanel> {
  double? _systemBrightness;

  @override
  void initState() {
    super.initState();
    if (widget.settings.followSystemBrightness) {
      _syncSystemBrightness();
    }
  }

  @override
  void didUpdateWidget(covariant WeReadThemePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.settings.followSystemBrightness &&
        widget.settings.followSystemBrightness) {
      _syncSystemBrightness();
    }
  }

  void _syncSystemBrightness() {
    IosDeviceReaderBridge.instance.getScreenBrightness().then((value) {
      if (mounted && value != null) {
        setState(() => _systemBrightness = value.clamp(0.05, 1.0));
      }
    });
  }

  Future<void> _pickBackground(BuildContext context, bool isDark) async {
    final cubit = context.read<ReaderBackgroundCubit>();
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failText = context.ui('未能设置背景图片');
    try {
      if (isDark) {
        await cubit.updateDarkBackground();
      } else {
        await cubit.updateLightBackground();
      }
    } catch (_) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(failText),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1600),
        ),
      );
    }
  }

  // Primary 4 cards matching Screenshot 12, followed by the remaining 3 presets.
  List<WeReadPaperTheme> _orderedThemes() {
    const primaryIds = ['white', 'warm', 'green', 'oled'];
    final primary = <WeReadPaperTheme>[];
    final extra = <WeReadPaperTheme>[];
    for (final id in primaryIds) {
      final found = findWeReadPaperThemeById(id);
      if (found != null) primary.add(found);
    }
    for (final theme in wereadPaperThemes) {
      if (!primaryIds.contains(theme.id)) extra.add(theme);
    }
    return [...primary, ...extra];
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final palette = widget.palette;
    final settings = widget.settings;
    final displayedBrightness =
        settings.followSystemBrightness && _systemBrightness != null
            ? _systemBrightness!
            : settings.brightness;
    final bgCubit = context.watch<ReaderBackgroundCubit?>();
    final bgPath =
        bgCubit == null
            ? null
            : (palette.isDark
                ? bgCubit.getDarkBackgroundPath()
                : bgCubit.getLightBackgroundPath());
    final hasBg = bgPath != null && bgPath.isNotEmpty;
    final ordered = _orderedThemes();

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: Thick brightness pill slider + 系统 toggle
          Row(
            children: [
              Expanded(
                child: WeReadPillSlider(
                  key: const ValueKey('weread-brightness-slider'),
                  value: displayedBrightness.clamp(0.05, 1.0),
                  min: 0.05,
                  max: 1.0,
                  height: 40,
                  thumbSize: 40,
                  trackColor: palette.pillTrackBg,
                  thumbColor: palette.thumbColor,
                  passiveLeading: Padding(
                    padding: const EdgeInsets.only(left: 13),
                    child: Icon(
                      CupertinoIcons.sun_max,
                      size: 17,
                      color: palette.secondaryInk,
                    ),
                  ),
                  onChanged:
                      (value) => widget.onUpdateSettings(
                        (current) => current.copyWith(
                          followSystemBrightness: false,
                          brightness: value,
                        ),
                      ),
                ),
              ),
              const SizedBox(width: 10),
              WeReadPressable(
                key: const ValueKey('weread-system-brightness'),
                pressedScale: 0.95,
                haptic: true,
                onTap:
                    () => widget.onUpdateSettings(
                      (current) => current.copyWith(
                        followSystemBrightness: !current.followSystemBrightness,
                      ),
                    ),
                child: AnimatedContainer(
                  duration:
                      reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 160),
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color:
                        settings.followSystemBrightness
                            ? palette.selectedCardBg
                            : palette.pillTrackBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color:
                          settings.followSystemBrightness
                              ? palette.accent
                              : Colors.transparent,
                      width: 1.3,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    context.ui('系统'),
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.25),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          settings.followSystemBrightness
                              ? FontWeight.w600
                              : FontWeight.w500,
                      color:
                          settings.followSystemBrightness
                              ? palette.accent
                              : palette.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Row 2: 颜色 (4 pure clean cards fitting full width + scrollable extras)
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              context.ui('颜色'),
              style: TextStyle(fontSize: 12.5, color: palette.secondaryInk),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = ((constraints.maxWidth - 30) / 4).clamp(
                58.0,
                160.0,
              );
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    for (var i = 0; i < ordered.length; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      _ColorCard(
                        theme: ordered[i],
                        width: cardWidth,
                        selected: palette.matchedThemeId == ordered[i].id,
                        palette: palette,
                        onTap: () => widget.onSelectTheme(ordered[i]),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),

          const SizedBox(height: 16),

          // Row 3: 背景 (visual stadium oval swatches matching Screenshot 12)
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              context.ui('背景'),
              style: TextStyle(fontSize: 12.5, color: palette.secondaryInk),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final slotCount = bgCubit != null ? 4 : 3;
              final clearReserve = hasBg ? 44.0 : 0.0;
              final gapTotal = (slotCount - 1) * 10.0;
              final swatchWidth =
                  ((constraints.maxWidth - clearReserve - gapTotal) / slotCount)
                      .clamp(52.0, 160.0);

              return Row(
                children: [
                  _BackgroundSwatch(
                    key: const ValueKey('weread-bg-pure'),
                    tooltip: context.ui('纯净'),
                    width: swatchWidth,
                    selected: !settings.eyeCareMode && !hasBg,
                    palette: palette,
                    onTap: () {
                      widget.onUpdateSettings(
                        (c) => c.copyWith(eyeCareMode: false),
                      );
                      if (hasBg && bgCubit != null) {
                        palette.isDark
                            ? bgCubit.deleteDarkBackground()
                            : bgCubit.deleteLightBackground();
                      }
                    },
                    child: ColoredBox(
                      color:
                          palette.isDark
                              ? palette.paper
                              : const Color(0xFFFFFFFF),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _BackgroundSwatch(
                    key: const ValueKey('weread-eyecare-toggle'),
                    tooltip: context.ui('柔光护眼'),
                    width: swatchWidth,
                    selected:
                        settings.eyeCareMode && settings.eyeCareStrength <= 0.18,
                    palette: palette,
                    onTap:
                        () => widget.onUpdateSettings(
                          (c) => c.copyWith(
                            eyeCareMode:
                                !(c.eyeCareMode && c.eyeCareStrength <= 0.18),
                            eyeCareStrength: 0.12,
                          ),
                        ),
                    child: CustomPaint(
                      painter: _PaperTexturePainter(
                        baseColor:
                            palette.isDark
                                ? const Color(0xFF2B2418)
                                : const Color(0xFFFAF5EA),
                        fiberColor:
                            palette.isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : const Color(0xFFDFD3BA).withValues(alpha: 0.55),
                        accentGlow:
                            palette.isDark
                                ? const Color(0xFF5A4424).withValues(alpha: 0.18)
                                : const Color(0xFFF3E2B8).withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _BackgroundSwatch(
                    key: const ValueKey('weread-eyecare-warm'),
                    tooltip: context.ui('暖纸护眼'),
                    width: swatchWidth,
                    selected:
                        settings.eyeCareMode && settings.eyeCareStrength > 0.18,
                    palette: palette,
                    onTap:
                        () => widget.onUpdateSettings(
                          (c) => c.copyWith(
                            eyeCareMode:
                                !(c.eyeCareMode && c.eyeCareStrength > 0.18),
                            eyeCareStrength: 0.24,
                          ),
                        ),
                    child: CustomPaint(
                      painter: _PaperTexturePainter(
                        baseColor:
                            palette.isDark
                                ? const Color(0xFF352716)
                                : const Color(0xFFF3E3C6),
                        fiberColor:
                            palette.isDark
                                ? Colors.white.withValues(alpha: 0.07)
                                : const Color(0xFFCBB187).withValues(alpha: 0.45),
                        accentGlow:
                            palette.isDark
                                ? const Color(0xFF755225).withValues(alpha: 0.24)
                                : const Color(0xFFE7C591).withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                  if (bgCubit != null) ...[
                    const SizedBox(width: 10),
                    _BackgroundSwatch(
                      key: const ValueKey('weread-bg-image'),
                      tooltip: context.ui(hasBg ? '换背景图' : '背景图'),
                      width: swatchWidth,
                      selected: hasBg,
                      palette: palette,
                      onTap: () => _pickBackground(context, palette.isDark),
                      child:
                          hasBg
                              ? Image.file(
                                File(bgPath),
                                fit: BoxFit.cover,
                                errorBuilder:
                                    (_, _, _) => _DefaultImageSwatchFill(
                                      isDark: palette.isDark,
                                    ),
                              )
                              : _DefaultImageSwatchFill(isDark: palette.isDark),
                    ),
                    if (hasBg) ...[
                      const SizedBox(width: 8),
                      Tooltip(
                        message: context.ui('清除背景图'),
                        child: WeReadPressable(
                          key: const ValueKey('weread-bg-clear'),
                          pressedScale: 0.9,
                          haptic: true,
                          onTap:
                              () =>
                                  palette.isDark
                                      ? bgCubit.deleteDarkBackground()
                                      : bgCubit.deleteLightBackground(),
                          child: Container(
                            width: 36,
                            height: 40,
                            decoration: BoxDecoration(
                              color: palette.pillTrackBg,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Icon(
                              CupertinoIcons.xmark,
                              size: 14,
                              color: palette.secondaryInk,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              );
            },
          ),

          // Smoothly expandable eye-care strength slider
          AnimatedSize(
            duration:
                reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child:
                settings.eyeCareMode
                    ? Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                        children: [
                          Text(
                            context.ui('护眼强度'),
                            textScaler: MediaQuery.textScalerOf(
                              context,
                            ).clamp(maxScaleFactor: 1.2),
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.secondaryInk,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: WeReadCompactPillSlider(
                              key: const ValueKey('weread-eyecare-slider'),
                              value: settings.eyeCareStrength.clamp(0.05, 0.35),
                              min: 0.05,
                              max: 0.35,
                              activeColor: palette.accent,
                              trackColor: palette.pillTrackBg,
                              thumbColor: palette.thumbColor,
                              onChanged:
                                  (v) => widget.onUpdateSettings(
                                    (current) =>
                                        current.copyWith(eyeCareStrength: v),
                                  ),
                            ),
                          ),
                        ],
                      ),
                    )
                    : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _ColorCard extends StatelessWidget {
  const _ColorCard({
    required this.theme,
    required this.width,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final WeReadPaperTheme theme;
  final double width;
  final bool selected;
  final WeReadChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isDarkCard = theme.dark;
    final unselectedBorder =
        theme.dark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.black.withValues(alpha: 0.08);

    return Tooltip(
      message: context.ui(theme.label),
      child: WeReadPressable(
        key: ValueKey('weread-theme-${theme.id}'),
        pressedScale: 0.95,
        haptic: true,
        onTap: onTap,
        child: AnimatedContainer(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
          width: width,
          height: 44,
          decoration: BoxDecoration(
            color: theme.paper,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected ? palette.accent : unselectedBorder,
              width: selected ? 1.8 : 0.8,
            ),
            boxShadow:
                !theme.dark && theme.id == 'white' && !selected
                    ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ]
                    : null,
          ),
          alignment: Alignment.center,
          child:
              isDarkCard
                  ? Icon(
                    CupertinoIcons.moon_fill,
                    size: 18,
                    color:
                        theme.id == 'oled'
                            ? palette.accent
                            : palette.accent.withValues(
                              alpha: selected ? 1.0 : 0.72,
                            ),
                  )
                  : null,
        ),
      ),
    );
  }
}

class _BackgroundSwatch extends StatelessWidget {
  const _BackgroundSwatch({
    super.key,
    required this.tooltip,
    required this.width,
    required this.selected,
    required this.palette,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final double width;
  final bool selected;
  final WeReadChromePalette palette;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Tooltip(
      message: tooltip,
      child: WeReadPressable(
        pressedScale: 0.95,
        haptic: true,
        onTap: onTap,
        child: AnimatedContainer(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
          width: width,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color:
                  selected
                      ? palette.accent
                      : (palette.isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.black.withValues(alpha: 0.09)),
              width: selected ? 1.8 : 0.8,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18.5),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _DefaultImageSwatchFill extends StatelessWidget {
  const _DefaultImageSwatchFill({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors:
              isDark
                  ? const [Color(0xFF28374A), Color(0xFF3E352D)]
                  : const [Color(0xFFD5E6F5), Color(0xFFF6E7D7)],
        ),
      ),
      child: Center(
        child: Icon(
          CupertinoIcons.photo,
          size: 16,
          color:
              isDark
                  ? Colors.white.withValues(alpha: 0.72)
                  : const Color(0xFF5A6D80),
        ),
      ),
    );
  }
}

/// Paints subtle organic paper weave / linen texture for eye-care ovals.
class _PaperTexturePainter extends CustomPainter {
  const _PaperTexturePainter({
    required this.baseColor,
    required this.fiberColor,
    required this.accentGlow,
  });

  final Color baseColor;
  final Color fiberColor;
  final Color accentGlow;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = baseColor);

    final glow =
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.35, -0.3),
            radius: 0.95,
            colors: [accentGlow, accentGlow.withValues(alpha: 0)],
          ).createShader(rect);
    canvas.drawRect(rect, glow);

    final fiberPaint =
        Paint()
          ..color = fiberColor
          ..strokeWidth = 0.75
          ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 14; i++) {
      final y = (i / 13) * size.height;
      final shift = (i % 3) * 7.0;
      canvas.drawLine(
        Offset(shift, y),
        Offset(size.width * 0.48 + shift, y + (i.isEven ? 1.2 : -1.0)),
        fiberPaint,
      );
      canvas.drawLine(
        Offset(size.width * 0.56 - shift * 0.4, y + 1.5),
        Offset(size.width, y - 0.5),
        fiberPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_PaperTexturePainter oldDelegate) =>
      baseColor != oldDelegate.baseColor ||
      fiberColor != oldDelegate.fiberColor ||
      accentGlow != oldDelegate.accentGlow;
}
