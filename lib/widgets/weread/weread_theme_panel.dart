import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wild/cubits/reader_background_cubit.dart';
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/services/ios_device_reader_bridge.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/weread/weread_progress_panel.dart'
    show WeReadPillSlider;

/// WeRead Theme & Brightness panel modeled directly after Screenshot 7:
/// - Row 1: Thick stadium brightness slider with sun icon + `系统` pill
/// - Row 2 (`颜色`): 4 primary large color cards (white / warm / green / black
///   with blue crescent moon), scrollable to reveal gray / deepBlue / dark
/// - Row 3 (`背景`): Stadium oval pills (`纯净` / `柔光护眼` / `暖纸护眼` / `背景图`)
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

  // Primary 4 cards matching Screenshot 7, followed by the remaining 3 presets.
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
    final palette = widget.palette;
    final settings = widget.settings;
    final displayedBrightness =
        settings.followSystemBrightness && _systemBrightness != null
            ? _systemBrightness!
            : settings.brightness;
    final bgCubit = context.watch<ReaderBackgroundCubit?>();
    final hasBg =
        bgCubit != null &&
        (palette.isDark
            ? bgCubit.getDarkBackgroundPath() != null
            : bgCubit.getLightBackgroundPath() != null);
    final thumbColor =
        palette.isDark ? const Color(0xFFF2F2F7) : const Color(0xFFFFFFFF);
    final ordered = _orderedThemes();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
                  height: 38,
                  thumbSize: 32,
                  trackColor: palette.surface,
                  thumbColor: thumbColor,
                  leading: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(
                      CupertinoIcons.sun_max,
                      size: 16,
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
              const SizedBox(width: 8),
              GestureDetector(
                key: const ValueKey('weread-system-brightness'),
                onTap:
                    () => widget.onUpdateSettings(
                      (current) => current.copyWith(
                        followSystemBrightness: !current.followSystemBrightness,
                      ),
                    ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  decoration: BoxDecoration(
                    color:
                        settings.followSystemBrightness
                            ? palette.activeChipBg
                            : palette.surface,
                    borderRadius: BorderRadius.circular(19),
                    border: Border.all(
                      color:
                          settings.followSystemBrightness
                              ? palette.accent
                              : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    context.ui('系统'),
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.25),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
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

          const SizedBox(height: 14),

          // Row 2: 颜色 (4 primary large cards + scrollable extra presets)
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 7),
            child: Text(
              context.ui('颜色'),
              style: TextStyle(fontSize: 12, color: palette.secondaryInk),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              // Fit exactly 4 primary color cards nicely across the viewport width
              final cardWidth = ((constraints.maxWidth - 30) / 4).clamp(
                62.0,
                140.0,
              );
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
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

          const SizedBox(height: 14),

          // Row 3: 背景 (stadium oval pills matching Screenshot 7)
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 7),
            child: Text(
              context.ui('背景'),
              style: TextStyle(fontSize: 12, color: palette.secondaryInk),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _BackgroundOvalPill(
                  key: const ValueKey('weread-bg-pure'),
                  label: context.ui('纯净'),
                  fill: palette.chromeBg,
                  selected: !settings.eyeCareMode && !hasBg,
                  palette: palette,
                  onTap: () {
                    widget.onUpdateSettings(
                      (c) => c.copyWith(eyeCareMode: false),
                    );
                    if (hasBg) {
                      palette.isDark
                          ? bgCubit.deleteDarkBackground()
                          : bgCubit.deleteLightBackground();
                    }
                  },
                ),
                const SizedBox(width: 10),
                _BackgroundOvalPill(
                  key: const ValueKey('weread-eyecare-toggle'),
                  label: context.ui('柔光护眼'),
                  fill:
                      palette.isDark
                          ? const Color(0xFF2B2418)
                          : const Color(0xFFFBF3E2),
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
                ),
                const SizedBox(width: 10),
                _BackgroundOvalPill(
                  key: const ValueKey('weread-eyecare-warm'),
                  label: context.ui('暖纸护眼'),
                  fill:
                      palette.isDark
                          ? const Color(0xFF352716)
                          : const Color(0xFFF3E2C1),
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
                ),
                if (bgCubit != null) ...[
                  const SizedBox(width: 10),
                  _BackgroundOvalPill(
                    key: const ValueKey('weread-bg-image'),
                    label: context.ui(hasBg ? '换背景图' : '背景图'),
                    fill: palette.surface,
                    selected: hasBg,
                    palette: palette,
                    onTap: () => _pickBackground(context, palette.isDark),
                  ),
                  if (hasBg) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      key: const ValueKey('weread-bg-clear'),
                      onTap:
                          () =>
                              palette.isDark
                                  ? bgCubit.deleteDarkBackground()
                                  : bgCubit.deleteLightBackground(),
                      child: Container(
                        width: 34,
                        height: 36,
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(
                          CupertinoIcons.xmark,
                          size: 14,
                          color: palette.secondaryInk,
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),

          if (settings.eyeCareMode) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  context.ui('护眼强度'),
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.2),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.secondaryInk,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      activeTrackColor: palette.accent,
                      inactiveTrackColor: palette.divider,
                      thumbColor: palette.accent,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 14,
                      ),
                    ),
                    child: Slider(
                      key: const ValueKey('weread-eyecare-slider'),
                      value: settings.eyeCareStrength.clamp(0.05, 0.35),
                      min: 0.05,
                      max: 0.35,
                      onChanged:
                          (v) => widget.onUpdateSettings(
                            (current) => current.copyWith(eyeCareStrength: v),
                          ),
                    ),
                  ),
                ),
              ],
            ),
          ],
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
    final isOled = theme.id == 'oled';
    return Tooltip(
      message: context.ui(theme.label),
      child: GestureDetector(
        key: ValueKey('weread-theme-${theme.id}'),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: width,
          height: 42,
          decoration: BoxDecoration(
            color: theme.paper,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  selected
                      ? palette.accent
                      : (theme.dark
                          ? Colors.white.withValues(alpha: 0.16)
                          : Colors.black.withValues(alpha: 0.10)),
              width: selected ? 1.8 : 0.8,
            ),
          ),
          alignment: Alignment.center,
          child:
              isOled
                  ? Icon(
                    CupertinoIcons.moon_fill,
                    size: 18,
                    color: palette.accent,
                  )
                  : (theme.id == 'white'
                      ? null
                      : Text(
                        context.ui(theme.label),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: MediaQuery.textScalerOf(
                          context,
                        ).clamp(maxScaleFactor: 1.15),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w400,
                          color: theme.ink.withValues(alpha: 0.72),
                        ),
                      )),
        ),
      ),
    );
  }
}

class _BackgroundOvalPill extends StatelessWidget {
  const _BackgroundOvalPill({
    super.key,
    required this.label,
    required this.fill,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final Color fill;
  final bool selected;
  final WeReadChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? palette.accent : palette.divider,
            width: selected ? 1.6 : 0.8,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.2),
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? palette.accent : palette.ink,
          ),
        ),
      ),
    );
  }
}
